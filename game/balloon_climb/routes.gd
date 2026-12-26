extends RefCounted
## Four lines per region. Each letter describes a landing, spaces group phrases.
## The spacing budget per leg keeps every checkpoint on the same world grid.
const KINDS := {
	".":"step", "*":"star", "S":"spring", "B":"boost", "F":"flag",
	"|":"beam", "=":"bar", "M":"shuttle", "!":"sweep", "C":"crumble",
	"L":"lunar", "R":"rocket", "o":"peg", ">":"belt", "W":"wind",
	"G":"gate", "P":"pendulum", "X":"rotor", "T":"pulse", "D":"drifter"
}
# Gravity and the forward length of each leg change at a region boundary.
const GRAVITY := [1.0,.96,.92,.88,.83,.78,.73,.68,.64,.60,.56,.52]
const LENGTH := [48,50,52,54,56,60,64,68,72,76,82,88]
const ROUTES := [
	# Kite Meadow. The first narrow beams and a pair of stepping stones.
	"..*. S..* ..SF", ".*.| ..*. S..F", "S..* |..| .*.F", "..oo .*S. .*|F",
	# The Rigging. Precision, split gates and sideways belts.
	".=*. .G.. =.*F", ".*|= .G*. |G.F", "S.*. >|=. .*>F", "oo*o o=oo *o|F",
	# Cloud Ferry. Chase the rail, then hop against the belt.
	".*M. ..S. .M*F", ".M.* >|M. .*|F", ".|*. MM.* So.F", "S.oM .*=| >M*F",
	# Honeycomb. Plan the exit before landing on a brittle tile.
	".C.* .S.. C.*F", ".*CC ..|* .C.F", "S.*G CM.* CC.F", "o*CC Co=o *ooF",
	# Jetstream. Boost shelves, crosswind fans and narrow catches.
	".B.. *.WB ..*F", ".*B. W|*. S.oF", "So.* WMB. .*|F", "o*CB oW*. B=oF",
	# Thunderheads. Pendulums and sweepers with different safe zones.
	".*!. .P.. .!*F", "S.*P .!o| .*!F", ".|*G P.o* !B.F", ".M.* G!.* PooF",
	# Sunset Relay. Single spinning bars, then conveyors and short catches.
	"S..* X.o* S..F", ".*S. S.|* XC.F", "oB.* >X.o *B.F", "So.* CS.o *X|F",
	# Polar Lights. Time the light bridges in low gravity.
	".L.. *T.L .o*F", ".*L. .M.* TT.F", "L.o* Po!* GB.F", "o*CL o.*T TToF",
	# Shooting Stars. The moving tiles start cracking too.
	"L.|* .!oD .*|F", ".C*. Lo|* DM.F", "o*MD o*CC Bo.F", "oo*o ooo* oooF",
	# Karman Gate. Swinging slalom, rotating crosses and rocket tunnels.
	".*Ro oC.* PoXF", "Ro.* B=o* Ro.F", "G!*D oR.| *XoF", "o*CC Ro.* TToF",
	# Solar Array. Long lateral cuts, opposing winds and timed pairs.
	"o*|= D.*G Xo|F", "GP*. LoM* C|oF", "Bo.* |X=! *WoF", "o*MD o!.* TTRF",
	# Orbital Dock. Precision gauntlet, timing gauntlet, then the mixed final.
	"oo*o oo=o o*oF", "TTo* Po!* XGoF", "W*Do o*TT T|oF", "BoG* XoDC o*RF"
]
# X offsets at each takeoff. Mirror and scale these as the turns get tighter.
const LINES := [
	[0,1,3,5,6,5,3,1,-1,-3,-4,-2,0],
	[0,-2,-4,-2,0,2,4,2,0,-2,-4,-2,0],
	[0,0,2,2,4,4,2,2,0,0,-2,-2,0],
	[0,2,0,-2,0,2,0,-2,0,2,0,-2,0],
	[0,0,0,-2,-4,-4,-4,-2,0,2,2,0,0],
	[0,-2,-4,-6,-4,-2,0,2,4,6,4,2,0],
	[0,2,2,0,2,2,0,-2,-2,0,-2,-2,0],
	[0,2,4,4,2,4,2,0,-2,0,-2,-2,0],
	[0,1,3,3,1,-1,-3,-3,-1,1,3,2,0],
	[0,0,0,0,2,0,-2,-4,-2,0,0,0,0],
	[0,2,0,2,4,2,0,0,-2,-4,-2,-2,0],
	[0,-1,-3,-5,-3,-1,-3,-1,1,3,5,3,0],
]
const LEAPS := {"S":Vector2(6.65,3.45), "B":Vector2(5.35,2.85),
	"L":Vector2(6.25,2.55), "R":Vector2(8.7,4.7)}

static func append(steps: Array, flags: Array) -> void:
	var distance := 105
	for n in ROUTES.size():
		var region := n/4
		var line: Array = LINES[(n*5+region)%LINES.size()]
		if n in [7,15,35,44]: line = LINES[3 if n==7 or n==44 else 6]
		var pattern: String = "."+ROUTES[n].replace(" ","")
		assert(pattern.length()==13 and pattern.ends_with("F") and pattern.count("*")==2)
		var gravity: float = GRAVITY[region]
		var length: int = LENGTH[region]
		var leaps := LEAPS.duplicate()
		# The boost shelf must stay above a single jump even in the lightest gravity.
		for key in ["B","L"]:
			leaps[key].y /= gravity
		var remaining := Vector2(48,18)
		var regular := 12
		for key: String in leaps:
			var count := pattern.count(key)
			remaining -= leaps[key]*count
			regular -= count
		var base_step := remaining/regular
		var difficulty := float(n)/47
		var spread := (1.02+.98*difficulty)*(-1 if n%3==1 else 1)
		var pos := Vector2(distance,36+n*18)
		for j in range(1,13):
			var prev := pattern[j-1]
			var key := pattern[j]
			var delta: Vector2 = leaps.get(prev,base_step)
			var x: float = line[j]*spread
			var size := Vector2(3.87,3.55).lerp(Vector2(1.95,2.1),difficulty)
			if leaps.has(prev): size = Vector2(4.5,3.65).lerp(Vector2(2.55,2.45),difficulty)
			match key:
				"|": size = Vector2(2.24-1.16*difficulty,3.65)
				"=": size = Vector2(4.2,2.25-1.0*difficulty)
				"o": size = Vector2.ONE*lerpf(2.35,1.04,difficulty)
				"!","P","G": size = Vector2(5.25,3.25)
				"X": size = Vector2(4.9,4.9)
				"M","D": size = Vector2(3.5-1.35*difficulty,3.3-.95*difficulty)
				"S","R","L","B": size = Vector2(3.65,3.28).lerp(Vector2(2.55,2.55),difficulty)
				"F": size = Vector2(8.5,6.2) if n==47 else Vector2(6.45,4.45)
			pos += delta*Vector2(length/48.0,1)
			if j==12:
				distance += length
				pos = Vector2(distance,36+18*(n+1))
				flags.append(steps.size())
			steps.append([x,pos.y,pos.x,size.x,size.y,KINDS[key],key=="*"])
