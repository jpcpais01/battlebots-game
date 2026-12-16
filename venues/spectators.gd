extends RefCounted
# One articulated template per detail level, shared by every bank. UV2 encodes
# rigid joint and laterality. The shader fits limbs to the moving joint centres.
static var models = {}
var vertices = PackedVector3Array()
var normals = PackedVector3Array()
var coords = PackedVector2Array()
var joints = PackedVector2Array()
var indices = PackedInt32Array()


static func model(full):
	if !models.has(full):
		models[full] = new().tailor(full)
	return models[full]


# A row is height, half-width, depth, then an optional depth offset.
func shell(joint, side, count, rows):
	for i in rows.size():
		var r = rows[i]
		var below = rows[max(0,i-1)]
		var above = rows[min(rows.size()-1,i+1)]
		var slope = (below[1]-above[1])/max(.001,above[0]-below[0])
		for j in count+1:
			var u = float(j)/count
			var a = TAU*(u-.5)
			var pos = Vector3(sin(a)*r[1], r[0], -cos(a)*r[2])
			if r.size()>3:
				pos.z += r[3]
			vertices.append(pos)
			normals.append(Vector3(sin(a),slope,-cos(a)).normalized())
			coords.append(Vector2(u,(r[0]-rows.front()[0])/(rows.back()[0]-rows.front()[0])))
			joints.append(Vector2(joint,side))
			if i and j:
				var k = vertices.size()-1
				indices.append_array(PackedInt32Array([k-count-2,k-count-1,k,k,k-1,k-count-2]))


func tailor(full):
	var n = 8 if full else 6
	# Jersey, neck and jaw to crown. Front of a spectator is local -Z.
	shell(0,0,n, [[-.057,.154,.118],[.105,.171,.118],[.332,.184,.128],
		[.46,.209,.117],[.5,.182,.087],[.54,.065,.063]])
	shell(1,0,6,[[.512,.071,.068],[.625,.058,.06,-.015]])
	var face = [[-.119,.047,.061,-.033],[-.074,.074,.091,-.011],[-.013,.086,.102],
		[.065,.084,.096,.008],[.113,.069,.079,.011],[.131,.024,.021,.013],[.133,.001,.001,.011]]
	if !full:
		face.remove_at(4)
	shell(2,0,10 if full else 6,face)
	if full:
		shell(3,0,8,[[.016,.093,.109],[.092,.095,.105,.004],[.133,.059,.069],[.145,.002,.001]])
		shell(4,0,6,[[.012,.089,.073,-.093],[.024,.085,.071,-.091]])
		shell(5,0,6,[[-.208,.093,.062,.073],[.003,.103,.071,.067],[.082,.083,.061,.049]])
	for side in [-1,1]:
		# Sleeve, upper arm, forearm and closed hand.
		var m = 5 if full else 4
		shell(6,side,m,[[-.054,.031,.034],[.013,.071,.071],[.156,.064,.067]])
		shell(7,side,m,[[.149,.056,.055],[.314,.038,.041]])
		shell(8,side,m,[[-.022,.037,.039],[.067,.046,.048],[.275,.028,.027]])
		shell(9,side,m,[[-.015,.026,.027],[.038,.044,.042],[.091,.033,.031],[.105,.003,.003]] if full else [[-.014,.033,.032],[.089,.036,.034]])
		if full and side==1:
			shell(10,side,4,[[-.018,.046,.014],[.129,.046,.014]])
		shell(11,side,m,[[-.04,.071,.076],[.391,.062,.063]])
		shell(12,side,m,[[-.034,.044,.042],[.353,.058,.067]])
		if full:
			shell(13,side,5,[[-.064,.057,.127,-.063],[-.021,.067,.135,-.061],[.031,.055,.061]])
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


static func bank(seats, material, full):
	var batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = model(full)
	batch.instance_count = seats.size()
	for i in seats.size():
		batch.set_instance_transform(i,seats[i][0])
		batch.set_instance_custom_data(i,seats[i][1])
	var node = MultiMeshInstance3D.new()
	node.multimesh=batch
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
