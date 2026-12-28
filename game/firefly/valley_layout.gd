extends RefCounted
## Metres in forest space. X runs downstream, +Z points back to Town.
const TILE := 24
const ORIGIN := Vector2i(-72,-56)
const GRID := Vector2i(6,5)
const DOCK := Vector3(50,0,13.8)
const RAFT := DOCK+Vector3(0,0,-4.3)
const CABINS := [Vector3(38,0,16),Vector3(59,0,16)]
const HABITATS := [35.,40.6,46.2,53.8,59.4,65.]
const SANCTUARY := [
	[[30,24],[38,21],[50,21],[59,21],[64,24]],
	[[38,21],[38,16]],[[59,21],[59,16]],[[50,14],[50,30],[50,42]],
	[[32,32],[36,30],[50,30],[63,30],[65,32],[65,34],[62,34],[50,34],[34,34],[32,32]],
	[[36,30],[32,34],[32,40],[36,42],[50,42],[62,42],[65,40]],
	[[30,24],[30,10],[30,4]]]

static func habitat(i: int) -> Vector3:
	return Vector3(HABITATS[i%6],0,26 if i<6 else 38)

const ROOT := "res://game/firefly/river_valley/"
const RIVER := [[-72,-16],[-50,-16],[-42,-14],[-33,-2],[-27,1],[-18,-1],[-8,0],[8,0],[15,1],[24,0],[31,-1],[39,3],[46,9],[54,9],[61,3],[69,-9],[72,-10]]
# Each pair of trails meets on a shared point. Keep the bridge and the ford
# straight so a child holding the joystick forward makes it across.
const PATHS := [
	[[0,64],[0,59],[-3,53],[-7,47],[-4,41],[2,37],[3,32],[0,26],[-2,18],[0,12],[-3,7],[-3,-7],[-6,-14],[-3,-21],[-7,-29],[-11,-35],[-6,-41]],
	[[-7,47],[-15,45],[-22,40],[-23,34],[-17,27],[-18,19],[-18,14],[-25,12],[-32,6],[-40,4],[-46,-3],[-46,-11],[-48,-16]],
	[[-2,18],[-9,20],[-18,14],[-11,9],[-3,7],[3,7],[4,4]],
	[[-25,12],[-25,5],[-24,-6],[-19,-13],[-13,-17],[-3,-21],[7,-19],[13,-13],[19,-12],[24,-7],[24,7],[18,14],[10,16],[0,12]],
	[[19,-12],[10,-9],[6,-6],[-3,-7]],
	[[18,14],[14,8],[3,7]],
	[[2,37],[10,43],[18,45],[27,40],[32,32],[30,24],[24,18],[18,14]],
	[[30,24],[39,21],[46,16],[50,14],[58,14],[62,10]],
	[[14,8],[24,7],[31,6],[39,12],[46,16]],
	[[24,-7],[30,-14],[37,-18],[42,-21],[38,-26],[30,-31],[21,-34],[11,-39],[-2,-37],[-6,-41]],
	[[38,-26],[46,-32],[51,-39],[57,-43]],
	[[42,-21],[51,-15],[55,-7],[51,0],[43,0],[37,-4],[24,-7]],
	[[-48,-16],[-45,-23],[-38,-27],[-34,-35],[-26,-42],[-15,-44],[-6,-41]],
	[[-38,-27],[-30,-20],[-19,-13]],
	[[-22,40],[-32,38],[-41,31],[-48,19],[-45,12],[-40,4]],
	[[-48,19],[-55,21],[-58,29],[-55,37],[-49,43],[-40,44],[-32,38]]]
# The river narrows under the bridge and opens into a wide launch pool.
static func channel(x: float) -> float:
	for i in range(1,RIVER.size()):
		var b: Array = RIVER[i]
		if x<=b[0]:
			var a: Array = RIVER[i-1]
			var u := inverse_lerp(float(a[0]),float(b[0]),x)
			var slope_a := 0.
			var slope_b := 0.
			if i>1 and a[1]!=b[1] and a[1]!=RIVER[i-2][1]:
				slope_a = float(b[1]-RIVER[i-2][1])/(b[0]-RIVER[i-2][0])
			if i+1<RIVER.size() and a[1]!=b[1] and b[1]!=RIVER[i+1][1]:
				slope_b = float(RIVER[i+1][1]-a[1])/(RIVER[i+1][0]-a[0])
			return lerpf(a[1],b[1],smoothstep(0,1,u))+(b[0]-a[0])*u*(1.-u)*((1.-u)*slope_a-u*slope_b)
	return -10.

static func width(x: float) -> float:
	return 1.+.72*(1.-smoothstep(0,12,absf(x-41)))+.43*(1.-smoothstep(1,10,absf(x+39)))

static func tile_name(key: Vector2i) -> String:
	return ROOT+"glade_%d_%d.res"%[key.x,key.y]
