extends Node3D
const Forge=preload("res://forge.gd")
const Spec=preload("res://spec.gd")
const Workshop=preload("res://workshop.gd")
const Rig=preload("res://rig.gd")
var paint
var parts
var stats
var chest
var head
var hips
var core
var limbs=[]
var shields=[]
var fractures=[]
var shadow
var knuckles=[]
var shafts=[]

func node(parent):
	var n=Node3D.new()
	parent.add_child(n)
	return n

func build(spec,ink):
	parts=spec.duplicate()
	paint=Spec.paints[ink]
	stats=Spec.stats(parts)
	scale=Vector3.ONE*stats[5]/192.
	hips=node(self)
	core=node(hips)
	chest=node(hips)
	head=node(chest)
	var w=Workshop.new(parts,paint)
	w.pelvis(hips)
	w.core(core)
	shields=[w.head(head),w.chest(chest)]
	for s in [-1,1]:
		var pieces=[]
		for j in 6: pieces.append(node(self))
		limbs.append(pieces)
		for j in 4: w.strut(pieces[[0,1,3,4][j]],j,s)
		knuckles.append(w.glove(pieces[2],s))
		w.boot(pieces[5],s)
		var piston=Forge.new()
		for q in [-1,1]:
			piston.rod(Vector3(.052*q,0,0),Vector3(.052*q,0,1),.03,"a4b7c8",8)
		shafts.append(piston.finish(pieces[2]))
	for i in 6:
		var f=Forge.new()
		var z=[.159,.218,.153,.104,.121,.111][i]
		for k in 6:
			var start=Vector3(-.081,-.027*k,z)
			var end=Vector3(.069,-.029*k+.035,z)
			var bend=(start+end)*.5+Vector3(.025*sin(k*2),-.031,.043)
			f.rod(start,bend,.009,"090d15",5)
			f.rod(bend,end,.007,"ec5725" if k%2 else "9cc7dc",5)
		fractures.append(f.finish([head,chest,core,limbs[0][0],limbs[0][2],limbs[0][4]][i]))
		fractures.back().visible=false
	pose({},0.)
	return self

func link(obj,begin,end):
	var y=(begin-end).normalized()
	var x=Vector3.RIGHT.slide(y).normalized()
	if x.length_squared()<.2: x=Vector3.UP.slide(y).normalized()
	obj.transform=Transform3D(Basis(x,y,x.cross(y)).scaled_local(Vector3(1,begin.distance_to(end)/.5,1)),begin)

func pose(state,time):
	var a=state if state.has("hip") else Rig.solve(parts,state,time)
	hips.transform=a.hip
	chest.transform=a.chest
	head.transform=a.head
	core.rotation=Vector3(0,a.twist,a.lean)
	for j in 2:
		var k=j*8
		var m=limbs[j]
		link(m[0],a[k],a[k+1])
		link(m[1],a[k+1],a[k+2])
		m[2].position=a[k+2]
		m[2].rotation=a[k+3]
		link(m[3],a[k+4],a[k+5])
		link(m[4],a[k+5],a[k+6])
		m[5].position=a[k+6]
		m[5].rotation=a[k+7]
		var ram=a.ram if a.side==2*j-1 else 0.
		knuckles[j].position.z=ram
		shafts[j].visible=ram>.001
		if ram>.001: shafts[j].scale.z=ram+.049

func damage(values,broken):
	for i in 6: fractures[i].visible=values[i]<17.
	for i in 2: shields[i].visible=values[i]>0.
	for j in 2:
		var m=limbs[j]
		m[0].visible=broken[3]!=j
		m[1].visible=m[0].visible
		m[2].visible=broken[4]!=j and m[0].visible
		m[4].visible=broken[5]!=j
		m[5].visible=m[4].visible

func salute():
	var hand=limbs[1][2] if limbs[1][2].visible else limbs[0][2]
	hand.rotation=Vector3(-.2,.24,0)
	if hand.has_meta("salute"): return
	hand.set_meta("salute",true)
	var f=Forge.new()
	for s in [-1,1]:
		var start=Vector3(.047*s,.084,.089)
		var end=Vector3(.124*s,.39,.075)
		f.rod(start,end,.043,"81919f",8)
		f.rod(end,end+Vector3.UP*.049,.043,"47edff",8,true)
	f.finish(hand)
