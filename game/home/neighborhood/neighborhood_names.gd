extends RefCounted
## Append names only: the index is the permanent block ID.
const NAMES := [
	"Cedar Grove", "Maple Hollow", "Fern Meadow", "Birch Crossing",
	"Brookside", "Pine Ridge", "Alder Court", "Foxglove Lane",
	"Juniper Green", "Sycamore Row", "Clover Hill", "Oak Close", "Willow Bend"
]

static func name_for(block: int) -> String:
	return NAMES[block] if block >= 0 and block < NAMES.size() else "Neighborhood %d" % (block+1)
