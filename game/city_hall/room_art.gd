extends "res://game/interiors/room_art.gd"

const ROUTE := preload("res://game/network/browser/city_hall_route.json")
const MOULD := Color("eae0bb")
const TEAL := Color("257a73")
const WOOD := Color("9f5e43")
const GOLD := Color("e4bd6c")
const ROSE := Color("d98f70")


func _build_special_room(_id: String, _profile: Dictionary) -> bool:
	room_shell(6.5,6.5,Color("dddac4"))
	# Pale terrazzo tiles lead the eye to the central public counter.
	box("TileRunner",Vector3(0,.005,.76),Vector3(3.48,.01,8.4),Color("a9c4a4"))
	for side in [-1.,1.]:
		box("TileBorder",Vector3(1.72*side,.011,.76),Vector3(.06,.012,8.4),MOULD)
		box("WallBaseboard",Vector3(6.46*side,.115,0),Vector3(.15,.23,12.8),WOOD)
		box("RearBaseboard",Vector3(3.12*side,.115,-6.46),Vector3(6.2,.23,.15),WOOD)
		piece("pottedPlant",Vector3(5.45*side,0,5.32),Vector3(.85,1.54,.85),0,true)
		piece("chairCushion",Vector3(4.68*side,0,2.2),Vector3(.94,1.12,1.),-side*PI*.5,true)
	# The top stays low enough for face-to-face conversation.
	box("Desk",Vector3(0,.49,-4.17),Vector3(4.24,.98,.76),TEAL,true,3)
	box("CounterTop",Vector3(0,1.03,-4.17),Vector3(4.44,.12,.83),WOOD)
	box("KickPlate",Vector3(0,.095,-3.78),Vector3(4.22,.16,.045),WOOD)
	for x in [-1.29,0.,1.29]:
		box("CounterInset",Vector3(x,.53,-3.776),Vector3(1.11,.53,.025),Color("479489"))
		box("CounterTrim",Vector3(x,.79,-3.762),Vector3(1.12,.021,.017),GOLD)
	box("TownLedger",Vector3(-1.42,1.12,-4.19),Vector3(.72,.073,.43),ROSE)
	box("LedgerPages",Vector3(-1.42,1.16,-4.14),Vector3(.66,.05,.34),MOULD)
	box("WelcomeBell",Vector3(1.53,1.16,-4.07),Vector3(.16,.14,.15),GOLD)
	var npc_at := Vector3(ROUTE.data.mayor[0],0,ROUTE.data.mayor[1])
	conversation_actor = piece("neighbors/mayor",npc_at,Vector3(0,1.78,0),0,false)
	box("MayorSign",Vector3(0,3.29,-6.40),Vector3(3.34,.7,.092),TEAL)
	label_3d("MAYOR",Vector3(0,3.29,-6.346),45,false)
	_board(Vector3(-3.72,2.28,-6.405),"VILLAGE GREEN","Park hiring • Mowing classes\nMowers stay at the park bay")
	_board(Vector3(3.72,2.28,-6.405),"TOWN NOTICE","Treasure hunt • Ask the Mayor\nHunt Champions is in the park")
	label_3d("TOWN",Vector3(0,2.81,6.42),42,false).rotation.y = PI
	return true


func _board(at: Vector3, title: String, note: String) -> void:
	box("NoticeFrame",at,Vector3(2.94,1.65,.12),WOOD)
	box("NoticePaper",at+Vector3(0,0,.07),Vector3(2.75,1.46,.027),TEAL)
	var header := label_3d(title,at+Vector3(0,.39,.10),34,false)
	header.pixel_size = .009
	header.modulate = GOLD
	var copy := label_3d(note,at+Vector3(0,-.14,.10),28,false)
	copy.pixel_size = .007
