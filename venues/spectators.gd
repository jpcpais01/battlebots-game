extends RefCounted
# One articulated template per detail level, shared by every bank. UV2 encodes
# joint region and laterality. The shader fits limbs to the moving joint centres.
enum Detail { ECO, BANK, RAIL }
# Per-cast swatches from the calm portrait sheet, in row order. Store
# these in instance color to avoid a texture fetch at every vertex.
const SKIN = [
	0xb88377, 0xb68579, 0x684436, 0xc98d78, 0xb57d69, 0xa87c75,
	0xbc836f, 0xaa796c, 0xbb7f6e, 0xb58474, 0xcf958b, 0xbd887d,
	0x794c40, 0x986859, 0xc08e7c, 0xb18279, 0xaa7061, 0xb07767,
	0xb58378, 0xbc836e, 0x815645, 0xcb9183, 0xc08578, 0xaa7361,
	0xaf7b6d, 0xc7897e, 0xbe8a7d, 0xb08072, 0xb68073, 0xbb8b7e,
	0xa3796f, 0xc78f7e, 0xa4705a, 0xbf7d77, 0xaf7662, 0x875b49,
]
const LONG_HAIR = [1,3,11,12,15,19,24,27,29,31]
static var models = {}
var vertices = PackedVector3Array()
var normals = PackedVector3Array()
var coords = PackedVector2Array()
var joints = PackedVector2Array()
var indices = PackedInt32Array()


static func model(detail):
	if !models.has(detail):
		models[detail] = new().tailor(detail)
	return models[detail]


# A row is height, half-width, depth, then an optional depth offset.
func shell(joint, side, count, rows):
	var previous = -1
	var prev_tip = false
	for i in rows.size():
		var r = rows[i]
		var below = rows[max(0,i-1)]
		var above = rows[min(rows.size()-1,i+1)]
		var slope = (below[1]-above[1])/max(.001,above[0]-below[0])
		# Use a triangle fan at endpoints (crown, fingertips, shoulder).
		var tip = (i == 0 or i == rows.size()-1) and r[1] <= .012
		var first = vertices.size()
		for j in (1 if tip else count):
			var u = float(j)/count
			var a = TAU*(u-.5) + (PI*.25 if joint==10 else 0.)
			if tip: a = 0.
			var pos = Vector3(sin(a)*r[1], r[0], -cos(a)*r[2])
			if tip: pos.z=0.
			if r.size()>3:
				pos.z += r[3]
			if joint == 2 and r.size() > 4:
				pos.z -= r[4]*maxf(0.,1.-absf(a)*2.65)
			vertices.append(pos)
			normals.append(Vector3.UP*signf(slope) if tip else Vector3(sin(a),slope,-cos(a)).normalized())
			coords.append(Vector2(u,(r[0]-rows.front()[0])/(rows.back()[0]-rows.front()[0])))
			joints.append(Vector2(joint,side))
		if i:
			for j in count:
				var next = (j+1)%count
				var a = previous if prev_tip else previous+j
				var b = first if tip else first+next
				if !prev_tip:
					indices.append_array(PackedInt32Array([a,previous+next,b]))
				if !tip:
					indices.append_array(PackedInt32Array([b,first+j,a]))
		previous = first
		prev_tip = tip


static func dress(material):
	material.set_shader_parameter("calm",preload("res://venues/focus.png"))
	material.set_shader_parameter("faces",preload("res://venues/faces.png"))
	material.set_shader_parameter("apparel",preload("res://venues/apparel.png"))


func tailor(detail):
	var full = detail == Detail.RAIL
	var eco = detail == Detail.ECO
	# Local -Z is forward. Draped hem, waist, rib cage, shoulder and collar.
	var jacket = [[-.065,.166,.126],[.03,.168,.132],[.16,.148,.115],
		[.34,.174,.129,-.01],[.457,.197,.1],[.498,.159,.079],[.54,.069,.061]]
	if !full:
		jacket.remove_at(1)
		jacket.remove_at(4)
	if eco:
		jacket.remove_at(1)
	shell(0,0,10 if full else 6,jacket)
	shell(1,0,4 if eco else 6,[[.497,.068,.071],[.623,.054,.06,-.022]])
	# Chin, mandible, lips, nose ridge, brows, temples, crown. The fifth
	# dimension projects only the nose, preserving a readable profile.
	var head = [[-.115,.026,.043,-.055],[-.086,.059,.069,-.029],
		[-.053,.071,.085,-.012,.003],[-.021,.078,.096,.0,.024],
		[.013,.079,.098,.005,.006],[.065,.082,.093,.008],
		[.104,.061,.071,.012],[.119,.003,.003,.012]]
	if !full:
		head.remove_at(2)
	if eco:
		head.remove_at(1)
	shell(2,0,14 if full else (6 if eco else 8),head)
	# Hair at the nape, with length and fullness controlled by the cast.
	var hair = [[-.194,.058,.043,.082],[-.118,.096,.061,.059],[-.023,.095,.075,.05],
		[.071,.086,.084,.027],[.12,.025,.032,.014]]
	if eco:
		hair.remove_at(1)
		hair.remove_at(2)
	shell(3,0,8 if full else (4 if eco else 6),hair)
	for side in [-1,1]:
		var m = 6 if full else 4
		if full:
			shell(4,side,5,[[-.035,.004,.008],[-.003,.014,.021],[.025,.008,.01]])
		if !eco:
			shell(3,side,5 if full else 3,[[-.211,.008,.022],[-.084,.022,.051],[.057,.012,.036]])
		# A single continuous sleeve. The middle ring bisects the elbow
		# angle, with a second ring over the triceps on the first row.
		var arm = [[-.057,.012,.014],[.014,.069,.074],[.126,.061,.067],
			[.254,.049,.049],[.302,.041,.046],[.372,.047,.045],[.563,.027,.028]]
		if !full:
			arm.remove_at(3)
		if eco:
			arm.remove_at(4)
		shell(6,side,m,arm)
		# Thumb and palm. Articulate each finger along its length at the rail.
		if !eco:
			shell(7,side,4 if full else 3,[[.012,.013,.013],[.057,.015,.013],[.079,.004,.005]])
		if full:
			shell(9,side,6,[[-.014,.028,.027],[.04,.023,.043],[.082,.017,.041],[.09,.011,.036]])
			for finger in 4:
				var tip = [.148,.158,.15,.128][finger]
				var offset = (finger-1.5)*.019
				shell(14+finger,side,3,[[.071,.015,.012,offset],[tip-.017,.011,.01,offset],[tip,.004,.005,offset]])
		elif eco:
			shell(9,side,4,[[-.016,.03,.029],[.067,.026,.043],[.137,.014,.028]])
		else:
			shell(9,side,4,[[-.016,.03,.029],[.067,.023,.042],[.132,.014,.033],[.142,.004,.017]])
		if side==1:
			shell(10,side,4,[[-.016,.052,.011],[.126,.052,.011],[.127,.001,.001]])
		# One trouser leg bends around a continuous knee ring.
		shell(11,side,3 if eco else m,[[0.,.084,.091],[.5,.068,.071],[1.,.045,.044]])
		if full:
			shell(13,side,6,[[-.064,.057,.127,-.063],[-.021,.067,.135,-.061],[.031,.055,.061]])
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_TEX_UV]=coords
	data[Mesh.ARRAY_TEX_UV2]=joints
	data[Mesh.ARRAY_INDEX]=indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	# Include raised arms and bent knees when culling the rest mesh.
	mesh.custom_aabb=AABB(Vector3(-.57,-.44,-.92),Vector3(1.14,1.96,1.33))
	return mesh


static func bank(seats, material, detail):
	var batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.use_colors = true
	batch.mesh = model(detail)
	batch.instance_count = seats.size()
	for i in seats.size():
		var face = floori(seats[i][1].r*36.)
		var tone = Color.hex(SKIN[face]<<8 | int(face in LONG_HAIR)*255)
		batch.set_instance_color(i,tone)
		batch.set_instance_transform(i,seats[i][0])
		batch.set_instance_custom_data(i,seats[i][1])
	var node = MultiMeshInstance3D.new()
	node.multimesh=batch
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
