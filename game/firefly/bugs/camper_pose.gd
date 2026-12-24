extends SkeletonModifier3D
## Walker-local, +Z forward and -X the carrying side. The modifier runs
## after locomotion and the skeleton restores the sampled clip each frame.
var rig: Skeleton3D


func _turn(bone: String, angles: Vector3) -> void:
	var id := rig.find_bone(bone)
	var t := rig.get_bone_global_pose(id)
	t.basis=Basis.from_euler(angles)*t.basis
	rig.set_bone_global_pose(id,t)


# Two segments plus 18 mm from wrist to centre of mitten. Preserve the
# sampled sleeve twist and solve the lower arm towards the grip each frame.
func _hand(side: String, goal: Vector3, weight: float, roll: float) -> Vector3:
	var arm := rig.find_bone("arm-"+side)
	var fore := rig.find_bone("elbow-"+side)
	var hand := rig.find_bone("wrist-"+side)
	var a := rig.get_bone_global_pose(arm)
	var b := rig.get_bone_global_pose(fore)
	var c := rig.get_bone_global_pose(hand)
	var u := b.origin-a.origin
	var v := c.origin-b.origin
	var length := u.length()
	var lower := v.length()+.018
	var d := (c.origin+v.normalized()*.018).lerp(goal,weight)-a.origin
	var dist := clampf(d.length(),.028,length+lower-.00035)
	d=d.normalized()
	var pole := Vector3(-.74 if side=="right" else .74,-.82,-.84)
	var bend := pole.slide(d).normalized()
	var along := (length*length-lower*lower+dist*dist)/(2.*dist)
	var elbow := d*along+bend*sqrt(maxf(0.,length*length-along*along))
	var forearm := (d*dist-elbow).normalized()
	var q := Basis(Quaternion(v.normalized(),forearm))
	a.basis=Basis(Quaternion(u.normalized(),elbow.normalized()))*a.basis
	b=Transform3D(q*b.basis,a.origin+elbow)
	c=Transform3D(Basis(forearm,roll)*q*c.basis,b.origin+forearm*v.length())
	rig.set_bone_global_pose(arm,a)
	rig.set_bone_global_pose(fore,b)
	rig.set_bone_global_pose(hand,c)
	return c*Vector3(0,.018,0)
