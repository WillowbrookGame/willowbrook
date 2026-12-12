extends RefCounted
## The four slots are free (0), fitted (-1), or reserved by a positive peer ID.
## No inventory or save data. A new group starts fresh when the glade empties.
const ROUTE := preload("res://game/network/browser/woods_route.json")
const MILL := 4
var slots := [0,0,0,0]


static func target(index: int) -> Vector3:
	var route: Dictionary = ROUTE.data
	var point: Array = route.mill if index==MILL else route.pieces[index]
	return Vector3(point[0],point[1],point[2])


func act(id: int, index: int, at: Vector3) -> void:
	if index<0 or index>MILL or at.distance_to(target(index))>3.25: return
	var held := slots.find(id)
	if index == MILL:
		if held >= 0: slots[held] = -1
	elif held < 0 and slots[index] == 0:
		slots[index] = id


func reconcile(entries: Dictionary) -> void:
	var here := false
	for row: Dictionary in entries.values():
		if row.zone == "woods": here = true; break
	if not here:
		slots.fill(0)
		return
	for i in slots.size():
		if slots[i]>0 and entries.get(slots[i],{}).get("zone") != "woods":
			slots[i] = 0
